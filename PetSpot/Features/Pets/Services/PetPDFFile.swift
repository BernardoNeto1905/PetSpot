//
//  PetPDFFile.swift
//  PetSpot
//
//  Created by Bernardo Neto on 07/12/2026.
//

import Foundation
import UIKit
import PDFKit
import SwiftUI

struct PetPDFFile: Identifiable {
    let id = UUID()
    let url: URL
}

enum PetPDFGenerator {

    static func generate(for pet: Pet) throws -> URL {

        let pageWidth: CGFloat = 595
        let pageHeight: CGFloat = 842
        let margin: CGFloat = 45

        let renderer = UIGraphicsPDFRenderer(
            bounds: CGRect(
                x: 0,
                y: 0,
                width: pageWidth,
                height: pageHeight
            )
        )

        let data = renderer.pdfData { context in

            var y: CGFloat = 0

            func startPage() {
                context.beginPage()
                y = 55

                let header = "PETSPOT"
                let headerAttributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.boldSystemFont(ofSize: 11),
                    .foregroundColor: UIColor.systemGreen
                ]

                (header as NSString).draw(
                    at: CGPoint(x: margin, y: 25),
                    withAttributes: headerAttributes
                )
            }

            func drawText(
                _ text: String,
                font: UIFont,
                color: UIColor = .darkGray,
                spacing: CGFloat = 9
            ) {
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineBreakMode = .byWordWrapping
                paragraph.lineSpacing = 3

                let attributes: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color,
                    .paragraphStyle: paragraph
                ]

                let attributed = NSAttributedString(
                    string: text,
                    attributes: attributes
                )

                let availableWidth = pageWidth - margin * 2

                let measured = attributed.boundingRect(
                    with: CGSize(
                        width: availableWidth,
                        height: .greatestFiniteMagnitude
                    ),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    context: nil
                )

                let height = ceil(measured.height) + spacing

                if y + height > pageHeight - 55 {
                    startPage()
                }

                attributed.draw(
                    in: CGRect(
                        x: margin,
                        y: y,
                        width: availableWidth,
                        height: height
                    )
                )

                y += height
            }

            func drawSection(_ title: String) {
                y += 12

                drawText(
                    title.uppercased(),
                    font: .boldSystemFont(ofSize: 13),
                    color: .systemGreen,
                    spacing: 10
                )
            }

            func drawField(_ title: String, _ value: String) {
                drawText(
                    "\(title): \(value)",
                    font: .systemFont(ofSize: 11),
                    spacing: 7
                )
            }

            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "pt_PT")
            formatter.dateStyle = .long

            startPage()

            drawText(
                "Ficha do Animal",
                font: .boldSystemFont(ofSize: 25),
                color: .black,
                spacing: 8
            )

            drawText(
                "Documento gerado pela aplicação PetSpot",
                font: .systemFont(ofSize: 10),
                color: .gray,
                spacing: 20
            )

            drawSection("Identificação")

            drawField("Nome", pet.name)
            drawField("Espécie", pet.species)
            drawField("Raça", pet.breed)
            drawField("Sexo", pet.gender)
            drawField(
                "Data de nascimento",
                formatter.string(from: pet.birthDate)
            )
            drawField("Idade", pet.ageString)

            drawSection("Identificação eletrónica")

            drawField(
                "Número de microchip",
                pet.microchipNumber.isEmpty
                    ? "Não registado"
                    : pet.microchipNumber
            )

            drawSection("Saúde")

            drawField(
                "Peso",
                pet.weight.map {
                    String(format: "%.1f kg", $0)
                } ?? "Não registado"
            )

            drawField(
                "Próxima vacinação",
                pet.nextVaccineDate.map {
                    formatter.string(from: $0)
                } ?? "Não registada"
            )

            drawSection("Medicação e cuidados especiais")

            let notes = pet.medicationNotes?
                .trimmingCharacters(in: .whitespacesAndNewlines)

            drawText(
                (notes?.isEmpty == false)
                    ? notes!
                    : "Sem notas registadas.",
                font: .systemFont(ofSize: 11),
                spacing: 12
            )

            y += 25

            drawText(
                "Documento informativo gerado com os dados disponíveis na ficha do animal. Não substitui o boletim de saúde ou os documentos emitidos por um médico veterinário.",
                font: .systemFont(ofSize: 9),
                color: .gray,
                spacing: 5
            )
        }

        let fileName = "PetSpot_\(safeFileName(pet.name)).pdf"

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(fileName)

        try data.write(to: url, options: .atomic)

        return url
    }

    private static func safeFileName(_ name: String) -> String {
        let invalidCharacters = CharacterSet
            .alphanumerics
            .union(CharacterSet(charactersIn: "-_"))

        let result = name
            .folding(
                options: [.diacriticInsensitive],
                locale: .current
            )
            .components(separatedBy: invalidCharacters.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "_")

        return result.isEmpty ? "Animal" : result
    }
}

struct PetPDFShareSheet: UIViewControllerRepresentable {

    let url: URL

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {
        UIActivityViewController(
            activityItems: [url],
            applicationActivities: nil
        )
    }

    func updateUIViewController(
        _ controller: UIActivityViewController,
        context: Context
    ) {}
}
